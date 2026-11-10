# frozen_string_literal: true

require "spec_helper"

RSpec.describe %(You may have ~ enter as a copy of an enchantment you control, except it has "At the beginning of your upkeep, you may exile ~. If you do, return it to the battlefield under its owner's control.") do
  include_context "two player game"

  let(:text) do
    "Parsed Echo Invocation {2}{U}\nEnchantment\n" \
      "You may have ~ enter as a copy of an enchantment you control, except it has \"At the beginning of your upkeep, you may exile ~. If you do, return it to the battlefield under its owner's control.\"\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedEchoInvocation)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let(:invocation) { Card("Parsed Echo Invocation", owner: p1) }

  def cast_invocation
    p1.hand.add(invocation)
    p1.add_mana(blue: 3)
    p1.cast(card: invocation) { |a| a.pay_mana(generic: { blue: 2 }, blue: 1) }
    game.stack.resolve!
    game.settle!
  end

  def copy_vortex
    ResolvePermanent("Monstrous Vortex", owner: p1)
    cast_invocation
    game.resolve_choice!
    game.resolve_choice!(target: p1.enchantments.first)
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "enters as a copy of an enchantment you control" do
    copy_vortex

    copy = p1.enchantments.find { _1.card == invocation }
    expect(copy.name).to eq("Monstrous Vortex")
  end

  it "stays as itself when the copy is declined" do
    ResolvePermanent("Monstrous Vortex", owner: p1)
    cast_invocation
    game.skip_choice!

    expect(p1.enchantments.map(&:name)).to include("Parsed Echo Invocation")
  end

  it "enters as itself with no other enchantment to copy" do
    cast_invocation

    expect(game.choices).to be_empty
    expect(p1.enchantments.map(&:name)).to eq(["Parsed Echo Invocation"])
  end

  it "gives the copy a blink choice at the beginning of your upkeep" do
    copy_vortex
    2.times { game.next_turn }
    go_to_main_phase!
    game.settle!

    expect(game.choices.first).to be_a(Magic::Cards::ParsedEchoInvocation::BlinkChoice)
  end

  it "has no blink ability when it did not copy anything" do
    cast_invocation
    2.times { game.next_turn }
    go_to_main_phase!
    game.settle!

    expect(game.choices).to be_empty
  end
end
