# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Copy target instant or sorcery spell" do
  include_context "two player game"

  before do
    unless Magic::Cards.const_defined?(:ParsedDoubleFlare)
      text = "Parsed Double Flare {1}{R}{R}\nInstant\n" \
             "Copy target instant or sorcery spell. You may choose new targets for the copy.\n"
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  def cast_shock_at_p2
    p1.add_mana(red: 1)
    p1.cast(card: Card("Shock", owner: p1)) { |a| a.pay_mana(red: 1).targeting(p2) }
  end

  it "copies the spell, dealing its effect twice" do
    cast_shock_at_p2
    p1.add_mana(red: 3)
    p1.cast(card: Card("Parsed Double Flare", owner: p1)) do |a|
      a.pay_mana(generic: { red: 1 }, red: 2).targeting(game.stack.spells.first)
    end
    game.stack.resolve!
    game.resolve_choice!
    game.resolve_choice!(target: p2)
    game.stack.resolve!

    expect(p2.life).to eq(20 - 4)
  end

  it "cannot target a creature spell" do
    p1.add_mana(green: 2)
    p1.cast(card: Card("Grizzly Bears", owner: p1)) { |a| a.pay_mana(generic: { green: 1 }, green: 1) }

    expect(Card("Parsed Double Flare", owner: p1).target_choices).to be_empty
  end
end
