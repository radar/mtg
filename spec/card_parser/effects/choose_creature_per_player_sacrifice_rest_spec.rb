# frozen_string_literal: true

require "spec_helper"

RSpec.describe "For each player, you choose a creature that player controls. Then each player sacrifices all other creatures..." do
  include_context "two player game"

  let(:text) do
    "Parsed Sift Out {4}{W}{W}\nSorcery\n" \
      "For each player, you choose a creature that player controls. Then each player sacrifices all other creatures they control that don't share a creature type with the chosen creature they control.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedSiftOut)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:elf) { ResolvePermanent("Wood Elves", owner: p1) } # Elf Scout
  let!(:scout) { ResolvePermanent("Grizzly Bears", owner: p1) } # Bear
  let!(:other_elf) { ResolvePermanent("Wood Elves", owner: p1) }
  let!(:opponent_bears) { ResolvePermanent("Grizzly Bears", owner: p2) }
  let!(:opponent_elf) { ResolvePermanent("Wood Elves", owner: p2) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "has each player keep the chosen creature and creatures sharing a type with it" do
    card = Card("Parsed Sift Out", owner: p1)
    p1.hand.add(card)
    p1.add_mana(white: 6)
    p1.cast(card:) { _1.pay_mana(generic: { white: 4 }, white: 2) }
    game.stack.resolve!

    game.resolve_choice!(target: elf)
    game.resolve_choice!(target: opponent_bears)
    game.tick!

    expect(p1.creatures).to contain_exactly(elf, other_elf)
    expect(p2.creatures).to contain_exactly(opponent_bears)
  end
end
