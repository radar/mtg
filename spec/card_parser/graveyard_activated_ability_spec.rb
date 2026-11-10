# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

# Rules::GraveyardActivatedAbility: "Sacrifice two Elves: Return ~ from your graveyard to your hand."
RSpec.describe "CardParser generated graveyard-activated abilities" do
  include CardParserHelpers
  include_context "two player game"

  before { go_to_main_phase! }

  let!(:card_class) do
    load_card(<<~TEXT)
      Test Returner {3}{B}
      Creature — Elf
      Sacrifice two Elves: Return ~ from your graveyard to your hand.
      2/2
    TEXT
  end
  let(:card) { card_class.new(game: game, owner: p1).tap { |c| p1.graveyard.add(c) } }
  let!(:elf_one) { ResolvePermanent("Wood Elves", owner: p1) }
  let!(:elf_two) { ResolvePermanent("Wood Elves", owner: p1) }

  it "returns the card to its owner's hand" do
    p1.activate_ability(ability: card.graveyard_abilities.first) do
      _1.pay_sacrifice(elf_one)
      _1.pay_sacrifice(elf_two)
    end
    game.stack.resolve!
    game.settle!

    expect(card.zone).to eq(p1.hand)
    expect(elf_one.card.zone).to be_graveyard
    expect(elf_two.card.zone).to be_graveyard
  end

  it "works at instant speed" do
    card
    current_turn.beginning_of_combat!

    expect(game.legal_actions(p1).grep(Magic::Actions::ActivateAbility).map { _1.ability.source }).to include(card)
  end
end
