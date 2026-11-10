# frozen_string_literal: true

require "spec_helper"

RSpec.describe "When you cast ~, if it was kicked, ..." do
  include_context "two player game"

  before do
    unless Magic::Cards.const_defined?(:ParsedKickedCaster)
      text = "Parsed Kicked Caster {1}{G}\nCreature — Elf\nKicker {G}\n" \
             "When you cast ~, if it was kicked, you gain 3 life.\n2/2\n"
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let(:card) { Card("Parsed Kicked Caster", owner: p1).tap { p1.hand.add(_1) } }

  def cast(kicked:)
    p1.add_mana(green: kicked ? 3 : 2)
    p1.cast(card:) do |action|
      action.pay_mana(green: 1, generic: { green: 1 })
      action.pay_kicker(green: 1) if kicked
    end
    game.settle!
    game.stack.resolve! until game.stack.empty?
    game.settle!
  end

  it "triggers when the kicker was paid" do
    cast(kicked: true)
    expect(p1.life).to eq(23)
  end

  it "does not trigger without the kicker" do
    cast(kicked: false)
    expect(p1.life).to eq(20)
  end
end
