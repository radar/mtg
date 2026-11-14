# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::Tokens::Map do
  include_context "two player game"

  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:map) do
    bears.create_token(token: described_class)
    game.settle!
    p1.permanents.by_name("Map").first
  end

  def explore_with_map(target = bears)
    p1.add_mana(green: 1)
    p1.activate_ability(ability: map.activated_abilities.first) do
      _1.pay_mana(generic: { green: 1 }).targeting(target)
    end
    game.stack.resolve!
  end

  def explored_events = game.current_turn.events.select { _1.is_a?(Magic::Events::PermanentExplored) }

  it "is an artifact Map token" do
    expect(map).to be_token
    expect(map.type?("Artifact")).to eq(true)
    expect(map.type?("Map")).to eq(true)
  end

  it "can only target a creature you control" do
    elves = ResolvePermanent("Wood Elves", owner: p2)
    ability = map.activated_abilities.first
    expect(ability.target_choices).to include(bears)
    expect(ability.target_choices).not_to include(elves)
  end

  it "can only be activated as a sorcery" do
    expect { explore_with_map }.to raise_error(Magic::IllegalAction)
  end

  context "in the main phase" do
    before { go_to_main_phase! }

    it "puts a revealed land into the hand, with no counter" do
      island = Card("Island", owner: p1)
      p1.library.add(island)
      explore_with_map

      expect(p1.hand.cards).to include(island)
      expect(bears.power).to eq(2)
      expect(game.choices).to be_empty
      expect(p1.permanents.by_name("Map")).to be_empty
      expect(explored_events.map(&:permanent)).to eq([bears])
      expect(explored_events.first).to be_land
    end

    context "revealing a nonland card" do
      let(:elves) { Card("Wood Elves", owner: p1) }

      before do
        p1.library.add(elves)
        explore_with_map
      end

      it "puts a +1/+1 counter on the creature and may put the card into the graveyard" do
        # The counter counts at once, while the graveyard choice is still pending.
        expect(bears.power).to eq(3)
        expect(explored_events).to be_empty

        game.resolve_choice!
        expect(p1.graveyard.cards).to include(elves)
        expect(explored_events.size).to eq(1)
        expect(explored_events.first.card).to eq(elves)
        expect(explored_events.first).to be_nonland
      end

      it "may leave the card on top" do
        game.skip_choice!
        expect(p1.library.first).to eq(elves)
        expect(explored_events.size).to eq(1)
      end
    end

    it "puts a counter on the creature when the library is empty" do
      [*p1.library.cards].each { p1.library.remove(_1) }
      explore_with_map

      expect(bears.power).to eq(3)
      expect(game.choices).to be_empty
      expect(explored_events.size).to eq(1)
      expect(explored_events.first.card).to be_nil
      expect(explored_events.first).not_to be_land
      expect(explored_events.first).not_to be_nonland
    end
  end

  describe "exploring more than once" do
    it "explores again once the first graveyard choice is made" do
      elves = Card("Wood Elves", owner: p1)
      island = Card("Island", owner: p1)
      p1.library.add(island)
      p1.library.add(elves)

      Magic::Choice::Explore.add(game:, actor: bears, times: 2)
      expect(bears.power).to eq(3)
      game.resolve_choice!

      expect(p1.graveyard.cards).to include(elves)
      expect(p1.hand.cards).to include(island)
      expect(bears.power).to eq(3)
      expect(explored_events.map(&:card)).to eq([elves, island])
    end
  end

  it "still reveals and fires the explore event when the creature has left the battlefield" do
    elves = Card("Wood Elves", owner: p1)
    p1.library.add(elves)
    bears.destroy!
    game.settle!

    Magic::Choice::Explore.add(game:, actor: bears)
    game.skip_choice!

    expect(bears.counters.of_type(Magic::Counters::Plus1Plus1)).to be_empty
    expect(explored_events.map(&:card)).to eq([elves])
  end
end
