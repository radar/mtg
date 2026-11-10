# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Rules::EtbRetargetSpellToSelf do
  include_context "two player game"

  let(:text) do
    "Parsed Redirect Weird {2}{U}\nCreature — Weird\nFlash\n" \
      "When ~ enters, you may change the target of target instant or sorcery spell with a single target to ~.\n1/4\n"
  end

  let(:weird) { Card("Parsed Redirect Weird", owner: p2) }
  let(:dart) { Card("Lava Dart", owner: p1) }

  before do
    unless Magic::Cards.const_defined?(:ParsedRedirectWeird)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    p1.hand.items.clear
    p1.hand.add(dart)
    p2.hand.add(weird)
  end

  def cast_dart_at(target)
    p1.add_mana(red: 1)
    p1.cast(card: dart) { |a| a.pay_mana(red: 1); a.targeting(target) }
  end

  def flash_in_weird
    p2.add_mana(blue: 3)
    p2.cast(card: weird) { _1.pay_mana(generic: { blue: 2 }, blue: 1) }
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "changes the target of a single-target spell to itself" do
    cast_dart_at(p2)
    flash_in_weird
    game.resolve_choice!(target: game.stack.spells.last)
    game.settle!
    permanent = p2.permanents.by_name("Parsed Redirect Weird").first

    game.stack.resolve!
    game.settle!

    expect(p2.life).to eq(20)
    expect(permanent.damage).to eq(1)
  end

  it "lets the spell resolve unchanged when declined" do
    cast_dart_at(p2)
    flash_in_weird
    game.skip_choice!
    game.settle!
    game.stack.resolve!
    game.settle!

    expect(p2.life).to eq(19)
  end

  it "offers no choice when there is no spell on the stack" do
    flash_in_weird

    expect(game.choices).to be_empty
  end
end
